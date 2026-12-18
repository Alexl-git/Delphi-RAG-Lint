unit DLT.V170tcv.OutputFileEncoding;

/// <summary>Twin of run_output_file_encoding.ps1 (ENC-OUT remainder, owner ruling 2026-10-26): files a verb WRITES with --output follow --output-encoding exactly as stdout does. ascii (the default) -> 7-bit, non-ASCII as \uXXXX; utf8 -> UTF-8 without BOM; utf16 -> UTF-16LE without BOM. Verbs: butterfly text, butterfly json, sql --json; fixture: a unit file whose NAME carries U+00E9 U+0434.</summary>
/// <remarks>Check for check with the runner (3 verbs x 13 checks = 39: default and ascii 3 each, utf8 4, utf16 3; the runner's "file written" line prints only on failure, here a missing file fails every check of its mode). Each mode asserts its own bytes AND the absence of the other modes' bytes, so a run that ignores the flag cannot pass. Every engine call is a TT3.Go from the fixture folder (index) or the scratch folder; the files are read as raw bytes. Category V170tcv.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_output_file_encoding.ps1 twin.</summary>
  [TestFixture]
  [Category('V170tcv')]
  TDLV170tcvOutputFileEncodingTest = class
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
    procedure T1OutputFileEncodingCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T3s1.Common;

const
  VerbNames: array[0..2] of string = ('butterfly text', 'butterfly json', 'sql --output');
  ModeNames: array[0..3] of string = ('default', 'ascii', 'utf8', 'utf16');
  ModeDefault = 0;
  ModeAscii = 1;
  ModeUtf8 = 2;
  OddHi = $E9;
  OddCyr = $434;
  BomLen8 = 3;
  BomLen16 = 2;
  Bom8A = $EF;
  Bom8B = $BB;
  Bom8C = $BF;
  Bom16A = $FF;
  Bom16B = $FE;
  AsciiMax = 127;
  UnitSrc = 'unit EncUnit;'#10'interface'#10'procedure Noisy;'#10'procedure Caller;'#10'implementation'#10'procedure Noisy;'#10'begin'#10'end;'#10
    + 'procedure Caller;'#10'begin'#10'  Noisy;'#10'end;'#10'end.'#10;

function CheckNames(pVerb, pMode: Integer): TArray<string>;
begin
  var Nm: string:= VerbNames[pVerb] + ' --output [' + ModeNames[pMode] + ']';
  case pMode of
    ModeDefault, ModeAscii: Result:= [Nm + ' : non-empty', Nm + ' : 7-bit ASCII', Nm + ' : carries the \uXXXX escape (positive control)'];
    ModeUtf8: Result:= [Nm + ' : non-empty', Nm + ' : UTF-8 bytes of the name', Nm + ' : no BOM', Nm + ' : no \uXXXX escape (negative control)'];
  else
    Result:= [Nm + ' : non-empty', Nm + ' : UTF-16LE bytes of the name', Nm + ' : no BOM'];
  end;
end;

function AllIds: TArray<string>;
begin
  Result:= nil;
  for var V: Integer:= 0 to High(VerbNames) do
    for var M: Integer:= 0 to High(ModeNames) do
      Result:= Result + CheckNames(V, M);
end;

function HasBytes(const pHay, pNeedle: TBytes): Boolean;
begin
  Result:= False;
  for var I: Integer:= 0 to Length(pHay) - Length(pNeedle) do
  begin
    var J: Integer:= 0;
    while (J < Length(pNeedle)) and (pHay[I + J] = pNeedle[J]) do
      Inc(J);
    if J = Length(pNeedle) then
      Exit(True);
  end;
end;

function StartsWith3(const pB: TBytes; pA, pB2, pC: Byte): Boolean;
begin
  Result:= (Length(pB) >= BomLen8) and (pB[0] = pA) and (pB[1] = pB2) and (pB[2] = pC);
end;

procedure TDLV170tcvOutputFileEncodingTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v170tcv-outenc');
  try
    var Odd: string:= Chr(OddHi) + Chr(OddCyr);
    var Esc: string:= '\u00e9\u0434';
    var U8: TBytes:= TEncoding.UTF8.GetBytes(Odd);
    var U16: TBytes:= TEncoding.Unicode.GetBytes(Odd);
    var FxDir: string:= Fx.P('fx');
    TDirectory.CreateDirectory(FxDir);
    TFile.WriteAllText(TPath.Combine(FxDir, 'Enc' + Odd + '.pas'), StringReplace(UnitSrc, #10, #13#10, [rfReplaceAll]), TEncoding.ASCII);
    var Db: string:= Fx.P('e.sqlite');
    Fx.Cwd:= FxDir;
    TT3.Go(Fx, ['index', '.', '--db', Db, '--quiet']);
    Fx.Cwd:= '';
    var Verbs: array[0..2] of TArray<string>;
    Verbs[0]:= ['butterfly', '--qname', 'EncUnit.Noisy', '--format', 'text', '--db', Db];
    Verbs[1]:= ['butterfly', '--qname', 'EncUnit.Noisy', '--format', 'json', '--db', Db];
    Verbs[2]:= ['sql', '--query', 'select ''' + Odd + '''', '--db', Db, '--json'];
    for var V: Integer:= 0 to High(VerbNames) do
      for var M: Integer:= 0 to High(ModeNames) do
      begin
        var F: string:= Fx.P('o-' + StringReplace(VerbNames[V], ' ', '_', [rfReplaceAll]).Replace('-', '_') + '-' + ModeNames[M] + '.out');
        var Args: TArray<string>:= Verbs[V] + ['--output', F];
        if M > 0 then
          Args:= Args + ['--output-encoding', ModeNames[M]];
        TT3.Go(Fx, Args);
        var Ids: TArray<string>:= CheckNames(V, M);
        if not TFile.Exists(F) then
        begin
          for var Id: string in Ids do
            FRec.Add(Id, False, 'file not written: ' + F);
          Continue;
        end;
        var B: TBytes:= TFile.ReadAllBytes(F);
        FRec.Add(Ids[0], Length(B) > 0);
        case M of
          ModeDefault, ModeAscii:
            begin
              var High8: Boolean:= False;
              for var X: Byte in B do
                if X > AsciiMax then
                  High8:= True;
              FRec.Add(Ids[1], not High8);
              FRec.Add(Ids[2], TEncoding.ASCII.GetString(B).Contains(Esc));
            end;
          ModeUtf8:
            begin
              FRec.Add(Ids[1], HasBytes(B, U8));
              FRec.Add(Ids[2], not StartsWith3(B, Bom8A, Bom8B, Bom8C));
              FRec.Add(Ids[3], not TEncoding.UTF8.GetString(B).Contains(Esc));
            end;
        else
          FRec.Add(Ids[1], HasBytes(B, U16));
          FRec.Add(Ids[2], not ((Length(B) >= BomLen16) and (B[0] = Bom16A) and (B[1] = Bom16B)));
        end;
      end;
  finally
    Fx.Free;
  end;
end;

procedure TDLV170tcvOutputFileEncodingTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLV170tcvOutputFileEncodingTest.T1OutputFileEncodingCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1OutputFileEncodingCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLV170tcvOutputFileEncodingTest);

end.
