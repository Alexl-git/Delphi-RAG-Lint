unit DLT.T170p.IgnoreUtf8;

/// <summary>Twin of run_v167_IGNORE_UTF8.ps1: a .gitignore is read BOM first, else UTF-8, else ANSI (Windows-1252), so a rule naming a non-ASCII folder matches in all three encodings.</summary>
/// <remarks>Same four checks as the runner (P1 control: no ignore file, the unit under the non-ASCII folder IS indexed; U1 UTF-8 without BOM; U2 UTF-8 with BOM; U3 Windows-1252). Each case is a folder index into its own DB; the files table is read back with `sql`. Scratch folders come from TC4Fx and are deleted with it. Category T170p.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v167_IGNORE_UTF8.ps1 twin.</summary>
  [TestFixture]
  [Category('T170p')]
  TDLT170pIgnoreUtf8Test = class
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
    procedure P1IgnoreUtf8Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.TwinKit;

const
  KeepUnit = 'unit uKeep;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10;
  HiddenUnit = 'unit uHidden;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10;

  AUmlaut = $00E4;
  Utf8BomLead = $EF;
  Utf8BomMid = $BB;
  Utf8BomTail = $BF;
  Ansi1252 = 1252;

type
  TCaseSeen = record
    Keep: Boolean;
    Hidden: Boolean;
    Raw: string;
  end;

/// <summary>Builds one fixture tree, indexes it and reports which units landed in the files table.</summary>
function NewCase(const pTag: string; const pIgnoreBytes: TBytes; pHasIgnore: Boolean): TCaseSeen;
begin
  var Fx: TC4Fx:= TC4Fx.Create('t170ig' + pTag);
  try
    var DirName: string:= 'B' + Char(AUmlaut) + 'ckup';
    var Root: string:= Fx.P(pTag);
    TDirectory.CreateDirectory(TPath.Combine(Root, DirName));
    TFile.WriteAllText(TPath.Combine(Root, 'uKeep.pas'), KeepUnit, TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(TPath.Combine(Root, DirName), 'uHidden.pas'), HiddenUnit, TEncoding.ASCII);
    if pHasIgnore then
      TFile.WriteAllBytes(TPath.Combine(Root, '.gitignore'), pIgnoreBytes);
    TTwinKit.Eng(Fx, ['index', Root, '--db', Fx.Db]);
    var Q: string:= TTwinKit.Eng(Fx, ['sql', '--query', 'SELECT path FROM files', '--db', Fx.Db, '--json', '--limit', '0']).StdOut;
    Result.Raw:= Q;
    Result.Keep:= Q.Contains('uKeep.pas');
    Result.Hidden:= Q.Contains('uHidden.pas');
  finally
    Fx.Free;
  end;
end;

procedure TDLT170pIgnoreUtf8Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Rule: string:= '# OD-3 fixture'#10 + 'B' + Char(AUmlaut) + 'ckup/'#10;
  var Utf8: TBytes:= TEncoding.UTF8.GetBytes(Rule);
  var Bom: TBytes:= TBytes.Create(Utf8BomLead, Utf8BomMid, Utf8BomTail) + Utf8;
  var Ansi: TBytes:= TEncoding.GetEncoding(Ansi1252).GetBytes(Rule);
  var P1: TCaseSeen:= NewCase('p1', nil, False);
  FRec.Add('P1 control: no ignore file -> the unit under the non-ASCII folder IS indexed', P1.Keep and P1.Hidden, P1.Raw);
  var U1: TCaseSeen:= NewCase('u1', Utf8, True);
  FRec.Add('U1 UTF-8 .gitignore without BOM ignores the non-ASCII folder', U1.Keep and not U1.Hidden, U1.Raw);
  var U2: TCaseSeen:= NewCase('u2', Bom, True);
  FRec.Add('U2 UTF-8 .gitignore with BOM ignores the non-ASCII folder', U2.Keep and not U2.Hidden, U2.Raw);
  var U3: TCaseSeen:= NewCase('u3', Ansi, True);
  FRec.Add('U3 Windows-1252 .gitignore (invalid UTF-8) falls back to ANSI and ignores it', U3.Keep and not U3.Hidden, U3.Raw);
end;

procedure TDLT170pIgnoreUtf8Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170pIgnoreUtf8Test.P1IgnoreUtf8Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('P1IgnoreUtf8Check', ['P1 control: no ignore file -> the unit under the non-ASCII folder IS indexed', 'U1 UTF-8 .gitignore without BOM ignores the non-ASCII folder', 'U2 UTF-8 .gitignore with BOM ignores the non-ASCII folder', 'U3 Windows-1252 .gitignore (invalid UTF-8) falls back to ANSI and ignores it']);
  TDUnitX.RegisterTestFixture(TDLT170pIgnoreUtf8Test);

end.
