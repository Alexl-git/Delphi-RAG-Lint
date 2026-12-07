unit DLT.T4cs7.ExtGh28dpk;

/// <summary>Twin of run_v168_EXT_GH28DPK.ps1 (EXT168-GH28DPK, GitHub #28): a package source (.dpk) `contains` clause is stored as unit_uses rows of section package with the target file, as a program (.dpr) `uses` clause is; `requires rtl` produces none. P = positive controls, X = the extraction contract.</summary>
/// <remarks>9 runner checks -> 9 tests, 1:1. Spawned engine: index of the copied fixture tests\fixtures\v168\gh28dpk, then `sql --json`. Category t4cs7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v168_EXT_GH28DPK.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs7')]
  TDLT4cs7ExtGh28dpkTest = class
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
    procedure T4cs7ExtGh28dpkCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.StrUtils,
  System.Generics.Collections,
  DLT.TwinKit,
  DLT.T4cs7.Common;

const
  ID_IX = 'index built';
  ID_INS = 'instrument: unit_uses read back (>= 2 rows)';
  ID_P1A = 'P1 P.dpr uses A (section program, target A.pas)';
  ID_P1B = 'P1 P.dpr uses B (section program, target B.pas)';
  ID_P2 = 'P2 package symbol Pk exists';
  ID_P3 = 'P3 requires rtl produces no unit_uses row';
  ID_X1 = 'X1 Pk.dpk contains A -> unit_uses section package, target A.pas';
  ID_X2 = 'X2 Pk.dpk contains B -> unit_uses section package, target B.pas';
  ID_X3 = 'X3 Pk.dpk has exactly 2 unit_uses rows';

function Leaf(const pPath: string): string;
begin
  Result:= TPath.GetFileName(pPath);
end;

function RowMatches(const pUU: TTwinRows; pRow: Integer; const pSrcLeaf, pUnit, pSection, pTargetLeaf: string): Boolean;
begin
  Result:= SameText(Leaf(pUU.Cell(pRow, 'src')), pSrcLeaf);
  if Result and (pUnit <> '') then
    Result:= SameText(pUU.Cell(pRow, 'unit'), pUnit);
  if Result and (pSection <> '') then
    Result:= SameText(pUU.Cell(pRow, 'section'), pSection);
  if Result and (pTargetLeaf <> '') then
    Result:= SameText(Leaf(pUU.Cell(pRow, 'target')), pTargetLeaf);
end;

function CountOf(const pUU: TTwinRows; const pSrcLeaf, pUnit, pSection, pTargetLeaf: string): Integer;
begin
  Result:= 0;
  for var I: Integer:= 0 to pUU.Count - 1 do
    if RowMatches(pUU, I, pSrcLeaf, pUnit, pSection, pTargetLeaf) then
      Inc(Result);
end;
function Show(const pUU: TTwinRows; const pSrcLeaf: string): string;
begin
  Result:= '';
  for var I: Integer:= 0 to pUU.Count - 1 do
    if (pSrcLeaf = '') or SameText(Leaf(pUU.Cell(I, 'src')), pSrcLeaf) then
      Result:= Result + (if Result = '' then '' else ', ') + pUU.Cell(I, 'unit') + '/' + pUU.Cell(I, 'section') + '->' + Leaf(pUU.Cell(I, 'target'));
  if Result = '' then
    Result:= '<no rows>';
end;
procedure TDLT4cs7ExtGh28dpkTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs7gh28dpk');
  try
    var Log: string;
    FRec.Add(ID_IX, S7IndexFixture(Fx, 'tests\fixtures\v168\gh28dpk', Log), Log);
    var UU: TTwinRows:= S7Sql(Fx, 'SELECT f.path AS src, u.unit_name AS unit, u.section AS section, COALESCE(tf.path, '''') AS target FROM unit_uses u JOIN files f ON f.id = u.file_id LEFT JOIN files tf ON tf.id = u.target_file_id');
    FRec.Add(ID_INS, UU.Count >= 2, 'got ' + IntToStr(UU.Count));
    FRec.Add(ID_P1A, CountOf(UU, 'P.dpr', 'A', 'program', 'A.pas') = 1, Show(UU, 'P.dpr'));
    FRec.Add(ID_P1B, CountOf(UU, 'P.dpr', 'B', 'program', 'B.pas') = 1, Show(UU, 'P.dpr'));
    var Pk: TTwinRows:= S7Sql(Fx, 'SELECT qualified_name AS q FROM symbols WHERE kind = ''package''');
    FRec.Add(ID_P2, Pk.CountWhere(['q', 'Pk']) = 1, 'package rows=' + IntToStr(Pk.Count));
    FRec.Add(ID_P3, UU.CountWhere(['unit', 'rtl']) = 0, Show(UU, ''));
    FRec.Add(ID_X1, CountOf(UU, 'Pk.dpk', 'A', 'package', 'A.pas') = 1, Show(UU, 'Pk.dpk'));
    FRec.Add(ID_X2, CountOf(UU, 'Pk.dpk', 'B', 'package', 'B.pas') = 1, Show(UU, 'Pk.dpk'));
    FRec.Add(ID_X3, CountOf(UU, 'Pk.dpk', '', '', '') = 2, Show(UU, 'Pk.dpk'));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs7ExtGh28dpkTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs7ExtGh28dpkTest.T4cs7ExtGh28dpkCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4cs7ExtGh28dpkCheck', [ID_IX, ID_INS, ID_P1A, ID_P1B, ID_P2, ID_P3, ID_X1, ID_X2, ID_X3]);
  TDUnitX.RegisterTestFixture(TDLT4cs7ExtGh28dpkTest);

end.
