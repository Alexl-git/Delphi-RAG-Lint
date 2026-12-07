unit DLT.T4cs2.IndexNonansiPath;

/// <summary>Twin of run_index_nonansi_path.ps1 (companion of the non-ANSI identifier guard): a unit whose FOLDER and FILE NAME hold non-ANSI (Cyrillic) letters. The path used to be written as '?' per letter, so the file row named a file that does not exist, a path lookup (outline --in, incremental reindex) could not find its own row and a reindex inserted a SECOND row. files.path must be stored as the real UTF-8 path with no literal '?', `query --name` finds the class (control: an ASCII-path class), `outline --in &lt;the path&gt;` lists it, and a second index run keeps exactly ONE files row with the same id.</summary>
/// <remarks>9 runner checks -> 9 tests, 1:1 (ids = the runner's Check names). The fixture is generated from code points (this unit stays 7-bit ASCII) and written as UTF-8 without a BOM; every engine call is a SPAWNED engine. Category t4cs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_nonansi_path.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs2')]
  TDLT4cs2IndexNonansiPathTest = class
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
    procedure T1NonansiPathCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.TwinKit,
  DLT.T3s1.Common;

const
  ID_IDX = 'index exits 0';
  ID_STORED = 'files.path stored as the real UTF-8 path';
  ID_NOQ = 'no files.path holds a literal ?';
  ID_CTL = 'query --name TAsciiProbe finds the ASCII-path class';
  ID_Q = 'query --name TPathProbe finds the class in the non-ANSI unit';
  ID_OUTLINE = 'outline --in <non-ANSI path> lists TPathProbe';
  ID_IDX2 = 'second index exits 0';
  ID_ONE = 'reindex keeps ONE files row (no duplicate)';
  ID_SAMEID = 'reindex keeps the same file id';
  UNIT_TEXT = 'unit %s;'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  TPathProbe = class'#13#10'  public'#13#10'    procedure Go;'#13#10'  end;'#13#10#13#10 +
    'implementation'#13#10#13#10'procedure TPathProbe.Go;'#13#10'begin'#13#10'end;'#13#10#13#10'end.'#13#10;

function Utf8Hex(const pText: string): string;
begin
  Result:= '';
  for var B: Byte in TEncoding.UTF8.GetBytes(pText) do
    Result:= Result + IntToHex(B, 2);  // dl:ok concat-in-loop@f970 -- REVIEWED 2026-12-06 DTEST4C: a few characters per cell / line of a small fixture file
end;

/// <summary>The runner's `-match '^(..)*?3F'`: some byte of the hex text is 3F ('?').</summary>
function HexHasQuestion(const pHex: string): Boolean;
begin
  Result:= False;
  var I: Integer:= 0;
  while I + 1 < pHex.Length do
  begin
    if pHex.Substring(I, 2) = '3F' then
      Exit(True);
    Inc(I, 2);
  end;
end;

/// <summary>Number of rows of `query --name &lt;pName&gt; --json` whose kind is class.</summary>
function ClassRows(pFx: TC4Fx; const pName, pDb: string; out pTotal: Integer): Integer;
begin
  Result:= 0;
  pTotal:= 0;
  var Txt: string:= TT3.Go(pFx, ['query', '--name', pName, '--db', pDb, '--json']).StdOut;
  var B: Integer:= Txt.IndexOf('[');
  var J: TJSONValue:= (if B >= 0 then TJSONObject.ParseJSONValue(Txt.Substring(B)) else nil);
  try
    if J is TJSONArray then
      for var E: TJSONValue in TJSONArray(J) do
      begin
        Inc(pTotal);
        if C4Str(E, 'kind') = 'class' then
          Inc(Result);
      end;
  finally
    J.Free;
  end;
end;

procedure TDLT4cs2IndexNonansiPathTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs2nonansipath');
  try
    var Cy: string:= string(Char($043F)) + Char($0443) + Char($0442) + Char($044C);  // dl:ok magic-literal@f00f -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    var Src: string:= Fx.P('src');
    var Dir: string:= TPath.Combine(Src, Cy);
    TDirectory.CreateDirectory(Dir);
    var UnitName: string:= 'u' + Cy;
    var Pas: string:= TPath.Combine(Dir, UnitName + '.pas');
    var Text: string:= Format(UNIT_TEXT, [UnitName]);
    TFile.WriteAllText(Pas, Text, TUTF8Encoding.Create(False));
    TDirectory.CreateDirectory(TPath.Combine(Src, 'ascii'));
    TFile.WriteAllText(TPath.Combine(Src, 'ascii\uAsciiPath.pas'), Format(UNIT_TEXT, ['uAsciiPath']).Replace('TPathProbe', 'TAsciiProbe'), TEncoding.ASCII);
    var Db: string:= Fx.P('nonansi_path.sqlite');

    FRec.Add(ID_IDX, TT3.Go(Fx, ['index', Src, '--db', Db]).ExitCode = 0, '');
    var Rows: TTwinRows:= TT3.Sql(Fx, Db, 'select id, hex(path) as hp from files');
    var Want: string:= Utf8Hex(Cy + '\' + UnitName + '.pas');
    var Mine: Integer:= 0;
    var Qs: Integer:= 0;
    for var I: Integer:= 0 to Rows.Count - 1 do
    begin
      if Rows.Cell(I, 'hp').EndsWith(Want) then
        Inc(Mine);
      if HexHasQuestion(Rows.Cell(I, 'hp')) then
        Inc(Qs);
    end;
    FRec.Add(ID_STORED, Mine = 1, 'files=' + IntToStr(Rows.Count));
    FRec.Add(ID_NOQ, Qs = 0, 'rows with a ?=' + IntToStr(Qs));
    var Tot: Integer;
    FRec.Add(ID_CTL, ClassRows(Fx, 'TAsciiProbe', Db, Tot) = 1, 'rows=' + IntToStr(Tot));
    FRec.Add(ID_Q, ClassRows(Fx, 'TPathProbe', Db, Tot) = 1, 'rows=' + IntToStr(Tot));
    var O: string:= TT3.Go(Fx, ['outline', '--in', Pas, '--db', Db]).Both;
    FRec.Add(ID_OUTLINE, O.Contains('TPathProbe'), Copy(O, 1, 160));  // dl:ok large-magic-number@a9a6, magic-literal@a9a6 -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins; REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    FRec.Add(ID_IDX2, TT3.Go(Fx, ['index', Src, '--db', Db]).ExitCode = 0, '');
    var Rows2: TTwinRows:= TT3.Sql(Fx, Db, 'select id, hex(path) as hp from files');
    FRec.Add(ID_ONE, Rows2.Count = Rows.Count, 'before=' + IntToStr(Rows.Count) + ' after=' + IntToStr(Rows2.Count));
    var Id1: string:= '';
    var Id2: string:= '';
    var N2: Integer:= 0;
    for var I: Integer:= 0 to Rows.Count - 1 do
      if Rows.Cell(I, 'hp').EndsWith(Want) then
        Id1:= Rows.Cell(I, 'id');
    for var I: Integer:= 0 to Rows2.Count - 1 do
      if Rows2.Cell(I, 'hp').EndsWith(Want) then
      begin
        Id2:= Rows2.Cell(I, 'id');
        Inc(N2);
      end;
    FRec.Add(ID_SAMEID, (Mine = 1) and (N2 = 1) and (Id1 = Id2), 'ids ' + Id1 + ' / ' + Id2);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs2IndexNonansiPathTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs2IndexNonansiPathTest.T1NonansiPathCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1NonansiPathCheck', [ID_IDX, ID_STORED, ID_NOQ, ID_CTL, ID_Q, ID_OUTLINE, ID_IDX2, ID_ONE, ID_SAMEID]);
  TDUnitX.RegisterTestFixture(TDLT4cs2IndexNonansiPathTest);

end.
